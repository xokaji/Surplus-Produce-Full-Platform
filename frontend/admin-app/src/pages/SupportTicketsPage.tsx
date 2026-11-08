import {
  Button,
  Drawer,
  Form,
  Input,
  Select,
  Space,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import { getSupportTickets, updateSupportTicket } from '../api/supportTickets'
import type {
  SupportTicket,
  SupportTicketCategory,
  SupportTicketPriority,
  SupportTicketStatus,
  UpdateSupportTicketRequest,
} from '../api/types'

const statusOptions = [
  { label: 'All', value: 'All' },
  { label: 'Open', value: 'Open' },
  { label: 'InReview', value: 'InReview' },
  { label: 'WaitingUser', value: 'WaitingUser' },
  { label: 'Resolved', value: 'Resolved' },
  { label: 'Closed', value: 'Closed' },
]

const categoryOptions = [
  { label: 'All', value: 'All' },
  { label: 'Bug', value: 'Bug' },
  { label: 'OrderIssue', value: 'OrderIssue' },
  { label: 'PaymentIssue', value: 'PaymentIssue' },
  { label: 'AbuseReport', value: 'AbuseReport' },
  { label: 'AccountIssue', value: 'AccountIssue' },
  { label: 'FeatureRequest', value: 'FeatureRequest' },
]

const priorityOptions = [
  { label: 'All', value: 'All' },
  { label: 'Low', value: 'Low' },
  { label: 'Medium', value: 'Medium' },
  { label: 'High', value: 'High' },
  { label: 'Urgent', value: 'Urgent' },
]

const statusEditOptions = [
  { label: 'Open', value: 0 },
  { label: 'In Review', value: 1 },
  { label: 'Waiting User', value: 2 },
  { label: 'Resolved', value: 3 },
  { label: 'Closed', value: 4 },
]

const priorityEditOptions = [
  { label: 'Low', value: 0 },
  { label: 'Medium', value: 1 },
  { label: 'High', value: 2 },
  { label: 'Urgent', value: 3 },
]

export function SupportTicketsPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const qc = useQueryClient()
  const [selected, setSelected] = useState<SupportTicket | null>(null)
  const [statusFilter, setStatusFilter] = useState<string>('All')
  const [categoryFilter, setCategoryFilter] = useState<string>('All')
  const [priorityFilter, setPriorityFilter] = useState<string>('All')
  const [form] = Form.useForm<UpdateSupportTicketRequest>()

  const query = useQuery({
    queryKey: ['support-tickets', statusFilter, categoryFilter, priorityFilter],
    queryFn: () =>
      getSupportTickets(idToken, {
        status: statusFilter === 'All' ? undefined : statusFilter,
        category: categoryFilter === 'All' ? undefined : categoryFilter,
        priority: priorityFilter === 'All' ? undefined : priorityFilter,
      }),
  })

  const updateMutation = useMutation({
    mutationFn: ({ id, req }: { id: string; req: UpdateSupportTicketRequest }) =>
      updateSupportTicket(idToken, id, req),
    onSuccess: async () => {
      message.success('Ticket updated')
      await qc.invalidateQueries({ queryKey: ['support-tickets'] })
    },
  })

  const data = useMemo(() => query.data ?? [], [query.data])

  const openDrawer = (ticket: SupportTicket) => {
    setSelected(ticket)
    form.setFieldsValue({
      status: ticket.status,
      priority: ticket.priority,
      adminReply: ticket.adminReply ?? '',
    })
  }

  return (
    <div>
      <Space
        style={{ width: '100%', justifyContent: 'space-between', marginBottom: 12 }}
        align="start"
      >
        {/* <Typography.Title level={3} style={{ marginTop: 0 }}>
          Support Tickets
        </Typography.Title> */}
        <Space>
          <Select value={statusFilter} onChange={setStatusFilter} options={statusOptions} style={{ width: 140 }} />
          <Select value={categoryFilter} onChange={setCategoryFilter} options={categoryOptions} style={{ width: 160 }} />
          <Select value={priorityFilter} onChange={setPriorityFilter} options={priorityOptions} style={{ width: 140 }} />
        </Space>
      </Space>

      <Table<SupportTicket>
        rowKey={(t) => t.id}
        loading={query.isLoading}
        dataSource={data}
        onRow={(row) => ({ onClick: () => openDrawer(row) })}
        columns={[
          { title: 'Title', dataIndex: 'title' },
          { title: 'User', render: (_, t) => t.userName || t.userEmail },
          { title: 'Role', dataIndex: 'userRoleSnapshot' },
          { title: 'Category', dataIndex: 'category', render: (v) => categoryLabel(v) },
          { title: 'Priority', dataIndex: 'priority', render: (v) => priorityTag(v) },
          { title: 'Status', dataIndex: 'status', render: (v) => statusTag(v) },
          { title: 'Updated', dataIndex: 'updatedAt', render: (v) => new Date(v).toLocaleString() },
        ]}
      />

      <Drawer
        title="Support ticket details"
        width={620}
        open={!!selected}
        onClose={() => setSelected(null)}
        extra={
          selected ? (
            <Button
              type="primary"
              loading={updateMutation.isPending}
              onClick={async () => {
                if (!selected) return
                const values = await form.validateFields()
                await updateMutation.mutateAsync({
                  id: selected.id,
                  req: values,
                })
              }}
            >
              Save
            </Button>
          ) : null
        }
      >
        {selected ? (
          <Space direction="vertical" size={14} style={{ width: '100%' }}>
            <Typography.Text strong>{selected.title}</Typography.Text>
            <Typography.Paragraph style={{ marginBottom: 0 }}>{selected.description}</Typography.Paragraph>
            <Typography.Text type="secondary">
              User: {selected.userName || '-'} ({selected.userEmail || '-'})
            </Typography.Text>
            <Typography.Text type="secondary">
              Created: {new Date(selected.createdAt).toLocaleString()}
            </Typography.Text>
            <Form form={form} layout="vertical">
              <Form.Item name="status" label="Status">
                <Select options={statusEditOptions} />
              </Form.Item>
              <Form.Item name="priority" label="Priority">
                <Select options={priorityEditOptions} />
              </Form.Item>
              <Form.Item name="adminReply" label="Admin Reply">
                <Input.TextArea rows={5} placeholder="Type reply/notes for this ticket" />
              </Form.Item>
            </Form>
          </Space>
        ) : null}
      </Drawer>
    </div>
  )
}

function categoryLabel(value: SupportTicketCategory) {
  switch (value) {
    case 'Bug':
    case 'BugReport':
      return 'Bug Report'
    case 'OrderIssue':
      return 'Order Issue'
    case 'DeliveryIssue':
      return 'Delivery Issue'
    case 'PaymentIssue':
      return 'Payment Issue'
    case 'AbuseReport':
      return 'Abuse Report'
    case 'SellerIssue':
      return 'Seller Issue'
    case 'AccountIssue':
      return 'Account Issue'
    case 'FeatureRequest':
      return 'Feature Request'
    default:
      return String(value) || 'Other'
  }
}

function priorityTag(value: SupportTicketPriority) {
  if (value === 'Urgent') return <Tag color="red">Urgent</Tag>
  if (value === 'High') return <Tag color="orange">High</Tag>
  if (value === 'Medium') return <Tag color="blue">Medium</Tag>
  return <Tag>Low</Tag>
}

function statusTag(value: SupportTicketStatus) {
  if (value === 'Open') return <Tag color="gold">Open</Tag>
  if (value === 'InReview') return <Tag color="blue">In Review</Tag>
  if (value === 'WaitingUser') return <Tag color="purple">Waiting User</Tag>
  if (value === 'Resolved') return <Tag color="green">Resolved</Tag>
  return <Tag>Closed</Tag>
}
