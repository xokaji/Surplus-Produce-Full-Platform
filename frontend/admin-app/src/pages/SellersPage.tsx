import { Button, Popconfirm, Select, Table, Tag, Typography, message } from 'antd'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import { approveStore, getStores, rejectStore } from '../api/seller'
import type { SellerStore } from '../api/types'

const statusOptions = [
  { label: 'All', value: 'All' },
  { label: 'Pending', value: 'Pending' },
  { label: 'Approved', value: 'Approved' },
  { label: 'Rejected', value: 'Rejected' },
]

function statusTag(status: number) {
  if (status === 0) return <Tag color="gold">Pending</Tag>
  if (status === 1) return <Tag color="green">Approved</Tag>
  if (status === 2) return <Tag color="red">Rejected</Tag>
  return <Tag>Unknown</Tag>
}

export function SellersPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const qc = useQueryClient()

  const [status, setStatus] = useState<string>('All')

  const storesQuery = useQuery({
    queryKey: ['stores', status],
    queryFn: () => getStores(idToken, status === 'All' ? undefined : status),
  })

  const approveMutation = useMutation({
    mutationFn: (id: string) => approveStore(idToken, id),
    onSuccess: async () => {
      message.success('Store approved')
      await qc.invalidateQueries({ queryKey: ['stores'] })
    },
  })

  const rejectMutation = useMutation({
    mutationFn: (id: string) => rejectStore(idToken, id),
    onSuccess: async () => {
      message.success('Store rejected')
      await qc.invalidateQueries({ queryKey: ['stores'] })
    },
  })

  const data = useMemo(() => storesQuery.data ?? [], [storesQuery.data])

  return (
    <div>
      <div
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          alignItems: 'center',
        }}
      >
        <Typography.Title level={3} style={{ marginTop: 0 }}>
          Seller Stores
        </Typography.Title>
        <Select
          style={{ width: 200 }}
          value={status}
          onChange={setStatus}
          options={statusOptions}
        />
      </div>

      <Table<SellerStore>
        rowKey={(s) => s.id}
        loading={storesQuery.isLoading}
        dataSource={data}
        columns={[
          { title: 'Store', dataIndex: 'storeName' },
          { title: 'Owner', dataIndex: 'ownerFullName' },
          { title: 'Email', dataIndex: 'email' },
          { title: 'City', dataIndex: 'city' },
          { title: 'Status', dataIndex: 'status', render: (v) => statusTag(v) },
          {
            title: 'Actions',
            render: (_, s) => (
              <div style={{ display: 'flex', gap: 8 }}>
                <Popconfirm
                  title="Approve this store?"
                  onConfirm={() => approveMutation.mutate(s.id)}
                  disabled={s.status === 1}
                >
                  <Button
                    disabled={s.status === 1}
                    loading={approveMutation.isPending}
                  >
                    Approve
                  </Button>
                </Popconfirm>

                <Popconfirm
                  title="Reject this store?"
                  onConfirm={() => rejectMutation.mutate(s.id)}
                  disabled={s.status === 2}
                >
                  <Button
                    danger
                    disabled={s.status === 2}
                    loading={rejectMutation.isPending}
                  >
                    Reject
                  </Button>
                </Popconfirm>
              </div>
            ),
          },
        ]}
      />
    </div>
  )
}
