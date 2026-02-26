import { Button, Popconfirm, Table, Tag, Typography, message } from 'antd'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useAuth } from '../auth/AuthContext'
import { activateUser, getAllUsers, suspendUser } from '../api/admin'
import type { ApiUser } from '../api/types'

export function UsersPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const qc = useQueryClient()

  const usersQuery = useQuery({
    queryKey: ['users'],
    queryFn: () => getAllUsers(idToken),
  })

  const suspendMutation = useMutation({
    mutationFn: (id: string) => suspendUser(idToken, id),
    onSuccess: async () => {
      message.success('User suspended')
      await qc.invalidateQueries({ queryKey: ['users'] })
    },
  })

  const activateMutation = useMutation({
    mutationFn: (id: string) => activateUser(idToken, id),
    onSuccess: async () => {
      message.success('User activated')
      await qc.invalidateQueries({ queryKey: ['users'] })
    },
  })

  const data = usersQuery.data ?? []

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Users
      </Typography.Title>
      <Table<ApiUser>
        rowKey={(u) => u.id}
        loading={usersQuery.isLoading}
        dataSource={data}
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
            render: (v) => new Date(v).toLocaleString(),
          },
          {
            title: 'Actions',
            render: (_, u) => {
              if (u.isSuspended) {
                return (
                  <Button
                    onClick={() => activateMutation.mutate(u.id)}
                    loading={activateMutation.isPending}
                  >
                    Activate
                  </Button>
                )
              }

              return (
                <Popconfirm
                  title="Suspend this user?"
                  onConfirm={() => suspendMutation.mutate(u.id)}
                >
                  <Button danger loading={suspendMutation.isPending}>
                    Suspend
                  </Button>
                </Popconfirm>
              )
            },
          },
        ]}
      />
    </div>
  )
}
