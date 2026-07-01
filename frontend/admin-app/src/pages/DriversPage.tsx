import {
  Alert,
  Button,
  Descriptions,
  Drawer,
  Image,
  Popconfirm,
  Space,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import {
  approveDriver,
  getDrivers,
  rejectDriver,
  suspendDriver,
} from '../api/admin'
import type { DriverProfile } from '../api/types'

function approvalTag(profile: DriverProfile) {
  if (profile.isApproved) return <Tag color="green">Approved</Tag>
  return <Tag color="gold">Pending/Rejected</Tag>
}

function availabilityTag(profile: DriverProfile) {
  if (profile.isAvailable) return <Tag color="cyan">Available</Tag>
  return <Tag>Unavailable</Tag>
}

export function DriversPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const qc = useQueryClient()
  const [selected, setSelected] = useState<DriverProfile | null>(null)

  const query = useQuery({
    queryKey: ['drivers'],
    queryFn: () => getDrivers(idToken),
  })

  const approveMutation = useMutation({
    mutationFn: (id: string) => approveDriver(idToken, id),
    onSuccess: async () => {
      message.success('Driver approved')
      await qc.invalidateQueries({ queryKey: ['drivers'] })
    },
  })

  const rejectMutation = useMutation({
    mutationFn: (id: string) => rejectDriver(idToken, id),
    onSuccess: async () => {
      message.success('Driver rejected')
      await qc.invalidateQueries({ queryKey: ['drivers'] })
    },
  })

  const suspendMutation = useMutation({
    mutationFn: (id: string) => suspendDriver(idToken, id),
    onSuccess: async () => {
      message.success('Driver suspended')
      await qc.invalidateQueries({ queryKey: ['drivers'] })
    },
  })

  const data = useMemo(() => query.data ?? [], [query.data])

  return (
    <div>
      {/* <Typography.Title level={3} style={{ marginTop: 0 }}>
        Drivers
      </Typography.Title> */}

      <Table<DriverProfile>
        rowKey={(d) => d.id}
        loading={query.isLoading}
        dataSource={data}
        onRow={(row) => ({
          onClick: () => setSelected(row),
        })}
        columns={[
          { title: 'Applicant', dataIndex: 'applicantName' },
          { title: 'Email', dataIndex: 'applicantEmail' },
          { title: 'Phone', dataIndex: 'applicantPhone' },
          { title: 'Vehicle', dataIndex: 'vehicleType' },
          { title: 'Year', dataIndex: 'vehicleYear' },
          { title: 'License', dataIndex: 'licenseNumber' },
          {
            title: 'Radius (km)',
            dataIndex: 'maxDeliveryRadiusKm',
            render: (v: number) => v.toFixed(1),
          },
          {
            title: 'Completed',
            dataIndex: 'completedDeliveriesCount',
          },
          {
            title: 'Approval',
            render: (_, profile) => approvalTag(profile),
          },
          {
            title: 'Availability',
            render: (_, profile) => availabilityTag(profile),
          },
          {
            title: 'Created',
            dataIndex: 'createdAt',
            render: (v: string) => new Date(v).toLocaleString(),
          },
          {
            title: 'Actions',
            render: (_, profile) => (
              <Space>
                <Popconfirm
                  title="Approve this driver?"
                  onConfirm={() => approveMutation.mutate(profile.id)}
                >
                  <Button loading={approveMutation.isPending}>Approve</Button>
                </Popconfirm>
                <Popconfirm
                  title="Reject this driver?"
                  onConfirm={() => rejectMutation.mutate(profile.id)}
                >
                  <Button danger loading={rejectMutation.isPending}>
                    Reject
                  </Button>
                </Popconfirm>
                <Popconfirm
                  title="Suspend this driver?"
                  onConfirm={() => suspendMutation.mutate(profile.id)}
                >
                  <Button loading={suspendMutation.isPending}>Suspend</Button>
                </Popconfirm>
              </Space>
            ),
          },
        ]}
      />
      {query.isError && (
        <Alert
          style={{ marginTop: 12 }}
          type="error"
          showIcon
          message="Failed to load drivers"
          description={query.error instanceof Error ? query.error.message : 'Unknown error'}
        />
      )}

      <Drawer
        title="Driver profile details"
        open={!!selected}
        width={560}
        onClose={() => setSelected(null)}
        extra={
          selected ? (
            <Space>
              <Button onClick={() => approveMutation.mutate(selected.id)}>Approve</Button>
              <Button danger onClick={() => rejectMutation.mutate(selected.id)}>
                Reject
              </Button>
              <Button onClick={() => suspendMutation.mutate(selected.id)}>
                Suspend
              </Button>
            </Space>
          ) : null
        }
      >
        {selected ? (
          <Descriptions bordered size="small" column={1}>
            <Descriptions.Item label="ID">{selected.id}</Descriptions.Item>
            <Descriptions.Item label="User ID">{selected.userId}</Descriptions.Item>
            <Descriptions.Item label="Applicant name">
              {selected.applicantName || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="Applicant email">
              {selected.applicantEmail || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="Applicant phone">
              {selected.applicantPhone || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="Applicant profile image URL">
              {selected.applicantProfileImageUrl || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="Vehicle type">{selected.vehicleType}</Descriptions.Item>
            <Descriptions.Item label="Vehicle year">{selected.vehicleYear}</Descriptions.Item>
            <Descriptions.Item label="License">{selected.licenseNumber}</Descriptions.Item>
            <Descriptions.Item label="Registration">
              {selected.vehicleRegistrationNumber}
            </Descriptions.Item>
            <Descriptions.Item label="Vehicle image URL">
              {selected.vehicleImageUrl || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="NIC front image URL">
              {selected.nicFrontImageUrl || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="NIC back image URL">
              {selected.nicBackImageUrl || '-'}
            </Descriptions.Item>
            <Descriptions.Item label="Approved">
              {selected.isApproved ? 'Yes' : 'No'}
            </Descriptions.Item>
            <Descriptions.Item label="Available">
              {selected.isAvailable ? 'Yes' : 'No'}
            </Descriptions.Item>
            <Descriptions.Item label="Current latitude">
              {selected.currentLatitude}
            </Descriptions.Item>
            <Descriptions.Item label="Current longitude">
              {selected.currentLongitude}
            </Descriptions.Item>
            <Descriptions.Item label="Radius (km)">
              {selected.maxDeliveryRadiusKm}
            </Descriptions.Item>
            <Descriptions.Item label="Rating">{selected.rating}</Descriptions.Item>
            <Descriptions.Item label="Completed deliveries">
              {selected.completedDeliveriesCount}
            </Descriptions.Item>
            <Descriptions.Item label="Created">
              {new Date(selected.createdAt).toLocaleString()}
            </Descriptions.Item>
          </Descriptions>
        ) : null}
        {selected ? (
          <Space wrap style={{ marginTop: 16 }}>
            {selected.applicantProfileImageUrl ? (
              <Image width={220} src={selected.applicantProfileImageUrl} alt="Applicant Profile" />
            ) : null}
            {selected.vehicleImageUrl ? (
              <Image width={220} src={selected.vehicleImageUrl} alt="Vehicle" />
            ) : null}
            {selected.nicFrontImageUrl ? (
              <Image width={220} src={selected.nicFrontImageUrl} alt="NIC Front" />
            ) : null}
            {selected.nicBackImageUrl ? (
              <Image width={220} src={selected.nicBackImageUrl} alt="NIC Back" />
            ) : null}
          </Space>
        ) : null}
      </Drawer>
    </div>
  )
}
