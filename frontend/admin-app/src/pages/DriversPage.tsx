import {
  CarOutlined,
  CheckCircleOutlined,
  ClockCircleOutlined,
  CloseCircleOutlined,
  DownloadOutlined,
  EyeOutlined,
  ReloadOutlined,
  SafetyCertificateOutlined,
  SearchOutlined,
  StopOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Avatar,
  Button,
  Card,
  Col,
  Descriptions,
  Divider,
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
import {
  approveDriver,
  getDrivers,
  rejectDriver,
  suspendDriver,
} from '../api/admin'
import { resolveMediaUrl } from '../api/resolveUrl'
import type {
  DriverApprovalStatus,
  DriverProfile,
  DriverVehicleType,
} from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { ProtectedKycImage } from '../components/ProtectedKycImage'
import { exportCsv } from '../utils/exportCsv'

type StatusFilter = 'All' | DriverApprovalStatus
type VehicleFilter = 'All' | DriverVehicleType

function driverStatusTag(status: DriverApprovalStatus) {
  switch (status) {
    case 'Approved':
      return <Tag color="success">Approved</Tag>
    case 'Pending':
      return <Tag color="warning">Pending</Tag>
    case 'Rejected':
      return <Tag color="error">Rejected</Tag>
    case 'Suspended':
      return <Tag color="volcano">Suspended</Tag>
  }
}

function availabilityTag(profile: DriverProfile) {
  if (profile.status !== 'Approved') return <Tag>Offline</Tag>
  if (profile.isAvailable) return <Tag color="cyan">Online</Tag>
  return <Tag>Offline</Tag>
}

export function DriversPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()
  const [searchParams, setSearchParams] = useSearchParams()

  const initialStatus = (searchParams.get('status') as StatusFilter | null) ?? 'All'
  const [statusFilter, setStatusFilter] = useState<StatusFilter>(
    ['All', 'Pending', 'Approved', 'Rejected', 'Suspended'].includes(initialStatus)
      ? initialStatus
      : 'All',
  )
  const [vehicleFilter, setVehicleFilter] = useState<VehicleFilter>('All')
  const [search, setSearch] = useState('')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [actingId, setActingId] = useState<string | null>(null)
  const [moderationModal, setModerationModal] = useState<{
    driverId: string
    mode: 'reject' | 'suspend'
  } | null>(null)
  const [reasonForm] = Form.useForm<{ reason: string }>()

  useEffect(() => {
    const qStatus = searchParams.get('status') as StatusFilter | null
    if (
      qStatus &&
      ['All', 'Pending', 'Approved', 'Rejected', 'Suspended'].includes(qStatus)
    ) {
      setStatusFilter(qStatus)
    }
  }, [searchParams])

  const query = useQuery({
    queryKey: ['drivers'],
    queryFn: () => getDrivers(idToken!),
    enabled: Boolean(idToken),
  })

  const allDrivers = useMemo(() => query.data ?? [], [query.data])

  const selected = useMemo(
    () => allDrivers.find((d) => d.id === selectedId) ?? null,
    [allDrivers, selectedId],
  )

  const moderatingDriver = useMemo(
    () =>
      moderationModal
        ? allDrivers.find((d) => d.id === moderationModal.driverId) ?? null
        : null,
    [allDrivers, moderationModal],
  )

  const approveMutation = useMutation({
    mutationFn: async (id: string) => {
      setActingId(id)
      return approveDriver(idToken!, id)
    },
    onSuccess: async () => {
      message.success('Driver KYC approved')
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['drivers'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to approve driver')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const rejectMutation = useMutation({
    mutationFn: async ({ id, reason }: { id: string; reason?: string }) => {
      setActingId(id)
      return rejectDriver(idToken!, id, reason)
    },
    onSuccess: async () => {
      message.success('Driver application rejected')
      setModerationModal(null)
      reasonForm.resetFields()
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['drivers'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to reject driver')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const suspendMutation = useMutation({
    mutationFn: async ({ id, reason }: { id: string; reason?: string }) => {
      setActingId(id)
      return suspendDriver(idToken!, id, reason)
    },
    onSuccess: async () => {
      message.success('Driver suspended')
      setModerationModal(null)
      reasonForm.resetFields()
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['drivers'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to suspend driver')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const stats = useMemo(
    () => ({
      total: allDrivers.length,
      pending: allDrivers.filter((d) => d.status === 'Pending').length,
      approved: allDrivers.filter((d) => d.status === 'Approved').length,
      online: allDrivers.filter((d) => d.status === 'Approved' && d.isAvailable).length,
      rejectedOrSuspended: allDrivers.filter(
        (d) => d.status === 'Rejected' || d.status === 'Suspended',
      ).length,
    }),
    [allDrivers],
  )

  const filteredDrivers = useMemo(() => {
    const q = search.trim().toLowerCase()
    return allDrivers.filter((d) => {
      if (statusFilter !== 'All' && d.status !== statusFilter) return false
      if (vehicleFilter !== 'All' && d.vehicleType !== vehicleFilter) return false

      if (q) {
        const haystack = [
          d.applicantName,
          d.applicantEmail,
          d.applicantPhone,
          d.licenseNumber,
          d.vehicleRegistrationNumber,
          d.vehicleType,
          d.id,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }
      return true
    })
  }, [allDrivers, statusFilter, vehicleFilter, search])

  const openModerationModal = (
    driver: DriverProfile,
    mode: 'reject' | 'suspend',
  ) => {
    setModerationModal({ driverId: driver.id, mode })
    reasonForm.setFieldsValue({
      reason: driver.rejectionReason ?? '',
    })
  }

  const handleExportCsv = () => {
    exportCsv(
      `surplify-drivers-${statusFilter.toLowerCase()}.csv`,
      filteredDrivers.map((d) => ({
        DriverProfileId: d.id,
        UserId: d.userId,
        ApplicantName: d.applicantName,
        Email: d.applicantEmail,
        Phone: d.applicantPhone,
        VehicleType: d.vehicleType,
        VehicleYear: d.vehicleYear,
        PlateNumber: d.vehicleRegistrationNumber,
        LicenseNumber: d.licenseNumber,
        Status: d.status,
        IsOnline: d.isAvailable ? 'Yes' : 'No',
        RadiusKm: d.maxDeliveryRadiusKm,
        CompletedDeliveries: d.completedDeliveriesCount,
        Rating: d.rating,
        RejectionOrSuspensionReason: d.rejectionReason ?? '',
        CreatedAt: d.createdAt,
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
              title="Pending Driver KYC"
              value={stats.pending}
              valueStyle={{ color: stats.pending > 0 ? '#d97706' : undefined }}
              prefix={<ClockCircleOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Approved Fleet"
              value={stats.approved}
              valueStyle={{ color: '#16a34a' }}
              prefix={<CheckCircleOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Currently Online"
              value={stats.online}
              valueStyle={{ color: '#0284c7' }}
              prefix={<CarOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Rejected / Suspended"
              value={stats.rejectedOrSuspended}
              valueStyle={{
                color: stats.rejectedOrSuspended > 0 ? '#dc2626' : undefined,
              }}
              prefix={
                stats.rejectedOrSuspended > 0 ? (
                  <StopOutlined />
                ) : (
                  <CloseCircleOutlined />
                )
              }
            />
          </Card>
        </Col>
      </Row>

      {query.isError && (
        <Alert
          style={{ marginBottom: 16 }}
          type="error"
          showIcon
          message="Failed to load drivers"
          description={
            query.error instanceof Error ? query.error.message : 'Unknown error'
          }
          action={
            <Button size="small" danger onClick={() => void query.refetch()}>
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
              placeholder="Search applicant, phone, license, plate..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 280 }}
            />
            <Select<StatusFilter>
              value={statusFilter}
              onChange={(val) => {
                setStatusFilter(val)
                const next = new URLSearchParams(searchParams)
                if (val === 'All') next.delete('status')
                else next.set('status', val)
                setSearchParams(next, { replace: true })
              }}
              style={{ width: 170 }}
              options={[
                { label: 'All Statuses', value: 'All' },
                { label: 'Pending KYC', value: 'Pending' },
                { label: 'Approved', value: 'Approved' },
                { label: 'Rejected', value: 'Rejected' },
                { label: 'Suspended', value: 'Suspended' },
              ]}
            />
            <Select<VehicleFilter>
              value={vehicleFilter}
              onChange={setVehicleFilter}
              style={{ width: 150 }}
              options={[
                { label: 'All Vehicles', value: 'All' },
                { label: 'Bike', value: 'Bike' },
                { label: 'Bicycle', value: 'Bicycle' },
                { label: 'Car', value: 'Car' },
                { label: 'Van', value: 'Van' },
              ]}
            />
          </Space>

          <Space>
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredDrivers.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={query.isFetching} />}
              onClick={() => void query.refetch()}
            />
          </Space>
        </div>

        {/* Drivers Table */}
        <Table<DriverProfile>
          rowKey={(d) => d.id}
          loading={query.isLoading}
          dataSource={filteredDrivers}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(row) => ({
            onClick: () => setSelectedId(row.id),
          })}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} drivers`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No driver profiles match your selected filters"
              />
            ),
          }}
          columns={[
            {
              title: 'Applicant',
              render: (_, d) => (
                <Space size={10}>
                  <Avatar
                    src={resolveMediaUrl(d.applicantProfileImageUrl)}
                    icon={<CarOutlined />}
                  />
                  <div>
                    <Typography.Text strong style={{ display: 'block' }}>
                      {d.applicantName || 'Driver Applicant'}
                    </Typography.Text>
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                      {d.applicantPhone || d.applicantEmail || '-'}
                    </Typography.Text>
                  </div>
                </Space>
              ),
            },
            {
              title: 'Vehicle & Plate',
              render: (_, d) => (
                <div>
                  <Tag color="blue">
                    {d.vehicleType} ({d.vehicleYear})
                  </Tag>
                  <Typography.Text
                    code
                    style={{ display: 'block', fontSize: 11, marginTop: 2 }}
                  >
                    {d.vehicleRegistrationNumber || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'License No.',
              dataIndex: 'licenseNumber',
              render: (v: string) => (
                <Typography.Text code style={{ fontSize: 12 }}>
                  {v || '-'}
                </Typography.Text>
              ),
            },
            {
              title: 'Radius',
              dataIndex: 'maxDeliveryRadiusKm',
              render: (v: number) => `${Number(v || 0).toFixed(1)} km`,
            },
            {
              title: 'Deliveries',
              dataIndex: 'completedDeliveriesCount',
              sorter: (a, b) =>
                a.completedDeliveriesCount - b.completedDeliveriesCount,
            },
            {
              title: 'KYC Status',
              render: (_, profile) => (
                <div>
                  {driverStatusTag(profile.status)}
                  {(profile.status === 'Rejected' ||
                    profile.status === 'Suspended') &&
                    profile.rejectionReason && (
                      <Typography.Text
                        type="danger"
                        style={{
                          display: 'block',
                          fontSize: 11,
                          maxWidth: 180,
                          marginTop: 2,
                        }}
                        ellipsis={{ tooltip: profile.rejectionReason }}
                      >
                        {profile.rejectionReason}
                      </Typography.Text>
                    )}
                </div>
              ),
            },
            {
              title: 'Availability',
              render: (_, profile) => availabilityTag(profile),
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
              render: (_, profile) => {
                const isRowActing = actingId === profile.id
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
                      onClick={() => setSelectedId(profile.id)}
                    >
                      KYC
                    </Button>
                    <Popconfirm
                      title="Approve this driver?"
                      description="Grants dispatch radar access for live delivery broadcasts."
                      okText="Approve"
                      disabled={profile.status === 'Approved'}
                      onConfirm={() => approveMutation.mutate(profile.id)}
                    >
                      <Button
                        size="small"
                        type={profile.status === 'Pending' ? 'primary' : 'default'}
                        disabled={profile.status === 'Approved'}
                        loading={isRowActing && approveMutation.isPending}
                      >
                        Approve
                      </Button>
                    </Popconfirm>
                    <Button
                      size="small"
                      danger
                      disabled={profile.status === 'Rejected'}
                      loading={isRowActing && rejectMutation.isPending}
                      onClick={() => openModerationModal(profile, 'reject')}
                    >
                      Reject
                    </Button>
                    {profile.status === 'Approved' && (
                      <Button
                        size="small"
                        loading={isRowActing && suspendMutation.isPending}
                        onClick={() => openModerationModal(profile, 'suspend')}
                      >
                        Suspend
                      </Button>
                    )}
                  </Space>
                )
              },
            },
          ]}
        />
      </Card>

      {/* Live Driver KYC Inspection Drawer */}
      <Drawer
        title={
          selected
            ? `Driver KYC Inspection - ${selected.applicantName || selected.id.slice(0, 8)}`
            : 'Driver Profile Details'
        }
        open={Boolean(selected)}
        width={640}
        onClose={() => setSelectedId(null)}
        extra={
          selected ? (
            <Space>
              <Popconfirm
                title="Approve this driver profile?"
                disabled={selected.status === 'Approved'}
                onConfirm={() => approveMutation.mutate(selected.id)}
              >
                <Button
                  type="primary"
                  disabled={selected.status === 'Approved'}
                  loading={actingId === selected.id && approveMutation.isPending}
                >
                  Approve
                </Button>
              </Popconfirm>
              <Button
                danger
                disabled={selected.status === 'Rejected'}
                loading={actingId === selected.id && rejectMutation.isPending}
                onClick={() => openModerationModal(selected, 'reject')}
              >
                Reject
              </Button>
              <Button
                disabled={selected.status === 'Suspended'}
                loading={actingId === selected.id && suspendMutation.isPending}
                onClick={() => openModerationModal(selected, 'suspend')}
              >
                Suspend
              </Button>
            </Space>
          ) : null
        }
      >
        {selected && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            {(selected.status === 'Rejected' || selected.status === 'Suspended') &&
              selected.rejectionReason && (
                <Alert
                  type="error"
                  showIcon
                  message={`Driver ${selected.status}`}
                  description={`Reason recorded: ${selected.rejectionReason}`}
                />
              )}

            <Descriptions bordered size="small" column={2}>
              <Descriptions.Item label="Driver Profile ID" span={2}>
                <Typography.Text copyable>{selected.id}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="KYC Status">
                {driverStatusTag(selected.status)}
              </Descriptions.Item>
              <Descriptions.Item label="Live Availability">
                {availabilityTag(selected)}
              </Descriptions.Item>
              <Descriptions.Item label="Applicant Name">
                {selected.applicantName || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Phone">
                {selected.applicantPhone || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Email" span={2}>
                {selected.applicantEmail || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Vehicle">
                {selected.vehicleType} ({selected.vehicleYear})
              </Descriptions.Item>
              <Descriptions.Item label="Registration Plate">
                <Typography.Text code>
                  {selected.vehicleRegistrationNumber || '-'}
                </Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Driving License">
                <Typography.Text code>{selected.licenseNumber || '-'}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Max Radius">
                {selected.maxDeliveryRadiusKm} km
              </Descriptions.Item>
              <Descriptions.Item label="Completed Deliveries">
                {selected.completedDeliveriesCount}
              </Descriptions.Item>
              <Descriptions.Item label="Driver Rating">
                {Number(selected.rating || 0).toFixed(1)} ★
              </Descriptions.Item>
              <Descriptions.Item label="Last Known GPS" span={2}>
                {selected.currentLatitude.toFixed(5)},{' '}
                {selected.currentLongitude.toFixed(5)}
              </Descriptions.Item>
              <Descriptions.Item label="Applied At">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Updated At">
                {selected.updatedAt
                  ? new Date(selected.updatedAt).toLocaleString()
                  : '-'}
              </Descriptions.Item>
            </Descriptions>

            <Divider style={{ margin: '4px 0' }} />

            {/* Protected NIC KYC Scans */}
            <div>
              <Space size={6} style={{ marginBottom: 10 }}>
                <SafetyCertificateOutlined style={{ color: '#166534' }} />
                <Typography.Text strong>
                  Protected Sri Lankan NIC KYC Verification Documents
                </Typography.Text>
              </Space>
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: 14 }}>
                <ProtectedKycImage
                  url={selected.nicFrontImageUrl}
                  alt="NIC Front Scan"
                  width={255}
                  height={162}
                />
                <ProtectedKycImage
                  url={selected.nicBackImageUrl}
                  alt="NIC Back Scan"
                  width={255}
                  height={162}
                />
              </div>
            </div>

            {/* Vehicle & Applicant Photos */}
            {(resolveMediaUrl(selected.vehicleImageUrl) ||
              resolveMediaUrl(selected.applicantProfileImageUrl)) && (
              <div>
                <Typography.Text strong style={{ display: 'block', marginBottom: 10 }}>
                  Vehicle & Applicant Photos
                </Typography.Text>
                <Space wrap size={14}>
                  {resolveMediaUrl(selected.vehicleImageUrl) && (
                    <div>
                      <Image
                        width={255}
                        height={162}
                        src={resolveMediaUrl(selected.vehicleImageUrl)}
                        alt="Driver Vehicle"
                        style={{ borderRadius: 10, objectFit: 'cover' }}
                      />
                      <Typography.Text
                        type="secondary"
                        style={{ display: 'block', fontSize: 12, marginTop: 4 }}
                      >
                        Vehicle Photo
                      </Typography.Text>
                    </div>
                  )}
                  {resolveMediaUrl(selected.applicantProfileImageUrl) && (
                    <div>
                      <Image
                        width={162}
                        height={162}
                        src={resolveMediaUrl(selected.applicantProfileImageUrl)}
                        alt="Applicant Portrait"
                        style={{ borderRadius: 10, objectFit: 'cover' }}
                      />
                      <Typography.Text
                        type="secondary"
                        style={{ display: 'block', fontSize: 12, marginTop: 4 }}
                      >
                        Applicant Photo
                      </Typography.Text>
                    </div>
                  )}
                </Space>
              </div>
            )}
          </Space>
        )}
      </Drawer>

      {/* Reject / Suspend Driver Reason Modal */}
      <Modal
        title={
          moderatingDriver && moderationModal
            ? `${moderationModal.mode === 'reject' ? 'Reject Driver KYC' : 'Suspend Driver'} - ${moderatingDriver.applicantName}`
            : 'Driver Moderation'
        }
        open={Boolean(moderationModal && moderatingDriver)}
        onCancel={() => setModerationModal(null)}
        okText={
          moderationModal?.mode === 'reject'
            ? 'Confirm Rejection'
            : 'Confirm Suspension'
        }
        okButtonProps={{ danger: true }}
        confirmLoading={rejectMutation.isPending || suspendMutation.isPending}
        onOk={async () => {
          if (!moderationModal) return
          const values = await reasonForm.validateFields()
          if (moderationModal.mode === 'reject') {
            rejectMutation.mutate({
              id: moderationModal.driverId,
              reason: values.reason,
            })
          } else {
            suspendMutation.mutate({
              id: moderationModal.driverId,
              reason: values.reason,
            })
          }
        }}
      >
        <Form form={reasonForm} layout="vertical">
          <Form.Item
            name="reason"
            label={
              moderationModal?.mode === 'reject'
                ? 'Rejection Reason (Shown to Driver so they can resubmit KYC)'
                : 'Suspension Reason'
            }
            rules={[
              {
                required: true,
                message: 'Please provide a clear moderation reason',
              },
              { max: 400, message: 'Keep reason under 400 characters' },
            ]}
          >
            <Input.TextArea
              rows={4}
              placeholder={
                moderationModal?.mode === 'reject'
                  ? 'e.g., NIC back scan is blurry or license number does not match uploaded document. Please re-upload clear scans and resubmit.'
                  : 'e.g., Repeated post-pickup cancellations under investigation.'
              }
            />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
